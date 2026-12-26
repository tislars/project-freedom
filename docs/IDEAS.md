# Ideas for the next versions

> **Archived.** These ideas belong to the old game. That game is no longer in the code, only at tag [`v0.8`](https://github.com/tislars/project-freedom/tree/v0.8). The new one is in the [design](GAME-DESIGN.md).

**These were the proposals after v0.7. All are built in v0.8, except *Quiet hours*, *The Duchess* and *The long way round*, which Lars skipped for now.** The text below is as it was proposed. What was built can differ: the [design of v0.8](https://github.com/tislars/project-freedom/blob/v0.8/docs/GAME-DESIGN.md) has the rules, and the [ADRs](DECISIONS.md) say why. Lars asked for bigger ideas than the current rules and ADRs allow, so each idea says what it bends.

Five designers each took an angle: Commandos, Hearts of Iron 4, Red Alert 2, XCOM, and "what only this game can do". Their 35 ideas went to two critics. One looked for exploits and dull choices, the other checked them against the code and the enemy's thinking. What follows is merged and corrected, plus what the critics missed in all of them.

## What to read first

The game is good at one question: *how do I break that position?* These ideas add three more.

| New question | Ideas |
| --- | --- |
| How does he get home, and how do I? | Cut off, The blind side, The long way round |
| What if I'm wrong? | The signal, The stopwatch, The enemy fears what it can't see |
| What is this battle worth? | A battle that turns, Survivors, The long front |

**My advice for v0.8:** *Cut off*, *The blind side* together with *The enemy fears what it can't see*, and *Fire lane*. They work on every map we have, add one new order in total, and make the back of a unit as interesting as its front. *The signal* comes next.

**Not all at once.** Most battles should have at most two special things, or a turn of 1.5 minutes becomes 4. The core ideas are always on. The others belong to a map, or cost command points.

## Overview

Sizes: S is days, XL is a phase of its own. They are estimates.

| Idea | In one line | Size | My advice | Issue |
| --- | --- | --- | --- | --- |
| Cut off | Every unit needs an open way home. Close it, and a village that never broke from the front gives up. | M | v0.8 | [#90](https://github.com/tislars/project-freedom/issues/90) |
| The blind side | Units look where they face. Behind them they see almost nothing, so you can walk up to an enemy who doesn't know you are there. | M | v0.8 | [#91](https://github.com/tislars/project-freedom/issues/91) |
| The enemy fears what it can't see | The enemy now forgets a unit that has been out of sight for 3 turns. An opponent like that is easy to sneak past. This gives it a healthy fear, which you can then use against it. | M | v0.8 | [#92](https://github.com/tislars/project-freedom/issues/92) |
| The signal | "Go when the machine gun has pinned them." An order can wait for something to happen instead of a beat. | M | Next | [#93](https://github.com/tislars/project-freedom/issues/93) |
| Fire lane | A machine gun can fire at ground instead of at an enemy. Three hexes become dangerous for everyone, also for those the gunner can't see. | M | v0.8 | [#94](https://github.com/tislars/project-freedom/issues/94) |
| Leave the gun | Machine guns, mortars and anti-tank guns are things on the map. Storm a crew, and turn its gun on its old owner. | M | Next | [#95](https://github.com/tislars/project-freedom/issues/95) |
| Combined arms | Rifles ride on tanks, scouts guide shells onto a moving enemy, and tanks roll on over a broken one. | M | Next | [#96](https://github.com/tislars/project-freedom/issues/96) |
| Codewords | Each turn you can overhear one word on the enemy's radio: his name for the plan he has just made. You don't know what HERON means, until you have watched him do it. | S | Quick trial | [#97](https://github.com/tislars/project-freedom/issues/97) |
| Command points | One small budget for everything special, so that ten new rules become one question: which plan do you pay for? | S | With the second special thing | [#98](https://github.com/tislars/project-freedom/issues/98) |
| The stopwatch | Once per battle you can stop the turn halfway, when things go wrong, and give two units new orders. | L | Later | [#99](https://github.com/tislars/project-freedom/issues/99) |
| Flight lines | Draw a straight line across the map. Next turn a plane follows it, beat by beat. Both sides can hear it coming. | L | Later | [#100](https://github.com/tislars/project-freedom/issues/100) |
| The long fuse | There is a charge under the bridge. You set the clock a turn ahead, and can't change it any more. | M | Later | [#101](https://github.com/tislars/project-freedom/issues/101) |
| The lost satchel | Let the enemy find your plan. It doesn't have to be true. | M | Later | [#102](https://github.com/tislars/project-freedom/issues/102) |
| Specialists | Named people with one trick each. One of them joins a unit of yours for a battle. | L | Later | [#103](https://github.com/tislars/project-freedom/issues/103) |
| Quiet hours | The battle starts before the enemy knows there is one. You sneak into place, and choose the beat on which everyone opens fire. | L | Later | [#104](https://github.com/tislars/project-freedom/issues/104) |
| The Duchess | An enormous railway gun stands on a siding between the armies. Both sides see its countdown. | L | Later | [#105](https://github.com/tislars/project-freedom/issues/105) |
| A battle that turns | You know the objective from turn 1, and it never changes. So the last turns are often a formality. This gives a battle a second act. | M | Later | [#106](https://github.com/tislars/project-freedom/issues/106) |
| The long way round | A unit can leave the map and come back somewhere else, two turns later. | M | Later | [#107](https://github.com/tislars/project-freedom/issues/107) |
| Choose your force | You see the map, the weather and who commands the enemy. Then you choose which units you bring. | M | Next | [#108](https://github.com/tislars/project-freedom/issues/108) |
| The long front | Replaces the planned run of seven battles. A small theatre, five weeks, two armies. You draw arrows between regions as you do in battle, and both sides move at once. Where arrows meet, you fight, with exactly the units that got there. | XL | In v0.8 | [#109](https://github.com/tislars/project-freedom/issues/109) |
| Veterans | A unit that survives learns something new to *do*. Never a higher number. | L | Later | [#110](https://github.com/tislars/project-freedom/issues/110) |
| Survivors | A unit that is shot to zero isn't simply gone. Its survivors lie on that hex for two turns. | M | Later | [#111](https://github.com/tislars/project-freedom/issues/111) |
| His file on you | One enemy commander follows you through the campaign and writes down your habits. You can read his file. So you can also write in it. | M | Later | [#112](https://github.com/tislars/project-freedom/issues/112) |

# The core grows

## Cut off

*M · inspired by Hearts of Iron 4 · [#90](https://github.com/tislars/project-freedom/issues/90)*

Every unit needs an open way home. Close it, and a village that never broke from the front gives up.

**Rules**
- At the end of each turn, a unit is cut off if there is no chain of open hexes to its own map edge. An entry area, or for an attacker an exit, also counts as a way home.
- A hex is closed when an unbroken enemy stands on it or watches it. A unit watches the hexes in its front within 2, engineers within 1. Pinned or rushing units, scouts and mortars don't watch.
- Your own unbroken unit keeps its hex open. Smoke stops watching, so it can reopen a road.
- Fire from the front **can break a cut-off unit**: the limit of 11 no longer protects it.
- A unit that is cut off at two checks in a row and is broken at the second **surrenders**. Never on the last turn.
- A unit that was itself cut off closes nothing. So a lone raider can be answered by cutting it off too.
- Both sides see which of their own units are cut off, and roughly where the way is closed, also if an unseen enemy does it.

**Example.** At Halden a tank can be in front of the only bridge in two turns. It cuts off five of the six defenders. Your machine gun, which could never do more than pin the rifles in the village, now breaks them on the next turn, and they surrender.

**The choice.** Your best unit in the enemy's rear wins slowly without storming. But it is alone there, can be cut off itself, and is missing at the front. The defender must decide whether to leave a good village while the road is still open.

**The enemy** gets two plans: *Close the bag* and *Reopen the way*.

**On the screen.** Select a unit and a thin pencil line shows its way home. A cut-off unit has a broken ring.

**Try first.** Only the check, the two effects and the two plans, on Halden, Orrin and Ostrel. One or two surrenders per battle is right.

**Bends:** "fire from the front never breaks a unit" gets one exception.

**For you to decide:** may a unit surrender, or is breaking enough?

## The blind side

*M · inspired by Commandos · [#91](https://github.com/tislars/project-freedom/issues/91)*

Units look where they face. Behind them they see almost nothing, so you can walk up to an enemy who doesn't know you are there.

**Rules**
- In front, sight stays as it is. Outside its front a unit sees a quiet enemy at 2 hexes in the open and 1 in cover, scouts at 4 and 2.
- A unit on a hill sees all round. Engines are heard and firing units are seen from every side, as now.
- **Surprise:** a foot unit that storms from outside the front of a steady enemy wins as if that enemy were pinned, if nobody on that side saw or heard it at the start of the turn.
- No surprise if the attacker fired this turn, or if the defender had a contact of any age within 3 hexes of where the attacker started. Tanks can't surprise.
- Mortars turn to the hex they shell, so they are no free lookout.

**Example.** A machine gun is dug in in a village, facing west. Your rifles got 3 hexes behind it unseen. They storm on beat 6: the gun loses 4 strength and is pushed out, towards your own line. Today that same storm costs your rifles 4 and fails.

**The choice.** Every unit that guards the rear is a gun less in front. As attacker you choose between two quick turns through the front and four slow ones around it.

**The enemy** gets two plans: *Creep* and *Rear guard*. Without them only you would profit, and it would soon feel cheap. That is why this belongs with *The enemy fears what it can't see*.

**On the screen.** The dark ground on the map already shows your own blind sides. Tap an enemy and its view lies on the map as a pale wedge. A small eye marks each step of your arrow inside one.

**Try first.** With and without it in automatic games, then two battles on Halden. Watch Kestrel: there the attacker won 10 of 30 instead of 16.

**Bends:** nothing. It changes the rule for sight.

**For you to decide:** is being surprised from behind exciting, or unfair?

## The enemy fears what it can't see

*M · inspired by Only this game · [#92](https://github.com/tislars/project-freedom/issues/92)*

The enemy now forgets a unit that has been out of sight for 3 turns. An opponent like that is easy to sneak past. This gives it a healthy fear, which you can then use against it.

**Rules**
- Both sides know the most units the other can have. The screen says: "You know of 6 of at most 10".
- When a contact disappears, the enemy remembers it as a **suspicion**: where it was, and how far it can have walked since.
- It tests its plans against one extra guess: the most dangerous missing unit turns up at the worst place it could have reached.
- It gets two kinds of plan for this: a rear guard, and a scout that looks where something went missing.
- It uses only what its own troops have seen, so it still doesn't cheat.
- You get the same help: tap an old contact to see how far it can be by now.

**Example.** On turn 2 the enemy sees your tanks north of the forest. Then they vanish behind it. For the next turns it keeps an anti-tank gun turned to the north. Your tanks are already on their way south.

**The choice.** Show a unit on purpose, and the enemy spends troops on a ghost. But a unit you show and pull back isn't fighting for a turn or two.

**On the screen.** A pale stain around an old contact that grows each turn.

**Try first.** Only the extra guess. Count in automatic games how often a hidden tank ties down a guard, and measure the thinking time.

**Bends:** nothing.

**For you to decide:** may the screen show how many units the enemy has at most?

## The signal

*M · inspired by Only this game · [#93](https://github.com/tislars/project-freedom/issues/93)*

"Go when the machine gun has pinned them." An order can wait for something to happen instead of a beat.

**Rules**
- A unit's order can start **on the signal**. One of your other units gives it.
- Three signals to choose from: the signaller reaches the end of its path, an enemy you chose is pinned or broken in its sight, or an enemy enters an area you chose, in its sight.
- The game checks after beats 1 to 5. The waiting units start on the next beat.
- At most two units wait for a signal, and they **don't fire until it comes**. If it never comes, they stay where they are.
- A signal is a light in the sky that both sides see, and the enemy sees who fired it. A broken signaller gives none.
- Two signals per battle. One that never goes up isn't used.

**Example.** Your rifles must storm a village after the machine gun pins it on beat 4. If the gun is hit first, the defenders are still steady, and a storm on beat 6 costs your rifles 4 strength. With a signal they stay in cover and lose nothing.

**The choice.** Fixed beats are quiet, and both units can fire. A signal is safe, but it costs volleys, shows where you are, and may leave half your force standing still. Which link in your plan is the weak one?

**The enemy** tries its storm plans both ways and uses what holds up best.

**On the screen.** A small flare after beat 6 in the bar: slide the start of an order onto it, then tap the signaller. The forecast says "Signal on beat 4", or "No signal: 2 units will wait".

**Try first.** Only the signal "this enemy is pinned", for three battles. If you use it every turn it is too cheap.

**Later.** One unit may have two orders: *if he comes this way, go there, otherwise stay.*

**Bends:** nothing.

**For you to decide:** do you want to plan for "what if", or does that take the tension out of it?

## Fire lane

*M · inspired by XCOM · [#94](https://github.com/tislars/project-freedom/issues/94)*

A machine gun can fire at ground instead of at an enemy. Three hexes become dangerous for everyone, also for those the gunner can't see.

**Rules**
- New order for machine guns: three connected hexes in its front, within 3. It fires at nothing else.
- On beats 2, 4 and 6 the lane hits every unit without armour in it that changed hex this turn, or that has no cover and isn't dug in. Friends too.
- It adds 2 suppression, or 3 on the beat the unit walks in. No damage. It can pin, but not break.
- Troops who are dug in or stay in cover sit it out. Otherwise one gun would pin a whole village.
- Smoke, fog and night don't stop it. Terrain does. Two lanes on one hex count once.
- The gun is seen as firing, and doesn't dig in that turn. The lane stays until you change it.

**Example.** Kestrel in the fog. Your lane lies along the road. Rifles you have never seen walk into it on beat 2 (3 suppression) and further on beat 4 (6): pinned in the open. If they had crossed the road instead, they would have taken 3 and walked on.

**The choice.** Aimed fire hurts and helps to break a unit, but needs a target. A lane works on what you only suspect, but shows your gun, spares tanks and blocks your own men.

**The enemy** puts lanes where most of your routes pass, and walks around the ones it sees.

**On the screen.** Tap the gun, tap *Fire lane*, drag over three hexes. During the turn dust jumps up along the band.

**Try first.** Automatic games on Kestrel and Halden. If the defender gains more than 10 points, make the lane two hexes long.

**Bends:** nothing.

**For you to decide:** should your own men be hit too? I suggest yes.

## Leave the gun

*M · inspired by Red Alert 2 · [#95](https://github.com/tislars/project-freedom/issues/95)*

Machine guns, mortars and anti-tank guns are things on the map. Storm a crew, and turn its gun on its old owner.

**Rules**
- When a gun crew breaks, is stormed or is destroyed, the gun stays on that hex. It blocks nothing, and is junk after 3 turns.
- The crew goes on without it: speed 3, range 1, attack 1 against soldiers and 0 against vehicles. It can hold a place, but not take one.
- Rifles, engineers or a crew without a gun can **man** a gun on their hex. That takes a full turn without moving or firing. If they are pinned at the end of it, it takes a turn longer.
- A unit that storms a crew can man its gun at the end of that same turn, if you chose that beforehand.
- They then are that gun unit, and keep their own name and strength.
- A barrage destroys an empty gun. Both sides remember empty guns as they last saw them.

**Example.** Your machine gun pins an anti-tank gun in a forest, and your rifles storm it on beat 6 and man the gun, facing east. Next turn enemy tanks come down the road to 4 hexes. Three volleys of 3 damage leave them with 1 strength.

**The choice.** A captured gun turns fast troops into a slow gun. Right if tanks are coming, wrong if you still need feet in the village.

**The enemy** sends a unit to an empty gun nearby, like it does for a cache.

**On the screen.** The empty gun is a small model without a base. When someone mans it, a base in their colour slides under it.

**Try first.** Count in automatic games how often a gun changes hands. About once a battle is right.

**Later.** Leave a gun on purpose, or spike it.

**Bends:** a unit can change its type.

**For you to decide:** may a crew survive without its gun, or is it lost with it?

## Combined arms

*M · inspired by Hearts of Iron 4, Red Alert 2 · [#96](https://github.com/tislars/project-freedom/issues/96)*

Rifles ride on tanks, scouts guide shells onto a moving enemy, and tanks roll on over a broken one.

Nearly every other idea adds an event or a secret, while rifles, tanks and scouts still only move, hold and storm. This gives them things to do together.

**Rules**
- **Ride.** Rifles or engineers next to a tank at the start of a turn can climb on. The tank leaves from beat 2. On a beat you choose they jump off onto a free hex beside it, and do nothing else that turn. A hit on the tank gives them 6 suppression. If they are pinned, they fall off there and then. With no free hex they stay on board.
- **Called fire.** Scouts that hold still can guide a barrage onto an enemy they see, instead of onto a hex. It lands where that enemy stands on that beat, if that is at most 1 hex from where it was, in range of the mortar and still in the scouts' sight.
- **Overrun.** A tank that storms a *broken* foot unit outside a forest or village doesn't stop there, but follows the rest of its path.

**Example.** On foot, rifles do 3 road hexes in a turn. On a tank that starts on beat 2 they do up to 8, and stand beside the village the same turn. But one anti-tank gun on that road stops both units at once.

**The choice.** Speed against two eggs in one basket. Guided shells don't miss a unit that shifts a hex, but your scouts must sit still where they can be found. An overrun carries your tanks deep, where they can be cut off.

**The enemy** gets *Ride* in its attack plans, and shoots at a loaded tank first.

**On the screen.** Drag the rifles onto the tank, and you see them sit on it. Drag the arrow of the tank and tap where they get off.

**Try first.** *Ride* alone, on The Ostrel road and Veldon. The other two are smaller and can follow.

**Bends:** two units can share a hex, for as long as one rides.

**For you to decide:** which of the three first?

## Codewords

*S · inspired by Only this game · [#97](https://github.com/tislars/project-freedom/issues/97)*

Each turn you can overhear one word on the enemy's radio: his name for the plan he has just made. You don't know what HERON means, until you have watched him do it.

**Rules**
- The enemy already chooses a kind of plan before you start: Hold, Trap, Flank, Storm, All out, Smoke or Advance. Each has a codeword.
- You hear the word only if your scouts, or a unit on a hill, stood still the whole turn before.
- You pencil in what you think it means. The game never confirms it during a battle. Studying the battle afterwards shows the truth.
- Each commander keeps his own words **for good**, so your codebook grows over the evenings.
- Capt. Threll lies once per battle. You know that he does, not when.
- The word never says which unit or which place.

**Example.** Against Varrick you hear ANVIL, and that turn his rifles storm a unit of yours that was pinned. Two battles later you hear ANVIL again, with 3rd Rifles pinned in a village. You let the others cover them before it happens.

**The choice.** Scouts that listen don't scout. And do you trust a meaning you saw only once?

**On the screen.** A strip of paper with one word and a crackle of radio. Tap it for the codebook.

**Try first.** This is the smallest idea of all, and no rule of the battle changes. Three battles, then ask yourself what each word meant.

**Bends:** only you get this, the enemy doesn't. The game says so.

**For you to decide:** is this fun, or homework?

# Big moments

## Command points

*S · inspired by Hearts of Iron 4 · [#98](https://github.com/tislars/project-freedom/issues/98)*

One small budget for everything special, so that ten new rules become one question: which plan do you pay for?

**Rules**
- Both sides start a battle with 3 command points, or 4 in one of 12 turns or more. They never come back.
- A signal costs 1, a stopwatch 1, a satchel 1 and a flight 2.
- The price replaces the limit per battle of each of these.
- You pay when it happens, not when you plan it. A signal that never goes up is free.
- You never see how many points the enemy has left. You can count what you have seen it use.
- Orders of ordinary units never cost anything.

**Example.** You have 3 points. A flight on the road and one signal for the storm. Or three signals and a careful attack. Or keep a stopwatch, because you don't trust that forest.

**The choice.** Spend early to win tempo, or keep a point for the disaster you can't see yet.

**The enemy** has the same points. Varrick spends early, Oslin saves, Threll buys satchels.

**On the screen.** Three small pins next to Execute.

**Try first.** Build it as soon as two of the special things exist, not earlier.

**Bends:** nothing. It is a pool that only shrinks, like the supplies.

**For you to decide:** one budget for all, or a fixed number of each?

## The stopwatch

*L · inspired by XCOM · [#99](https://github.com/tislars/project-freedom/issues/99)*

Once per battle you can stop the turn halfway, when things go wrong, and give two units new orders.

**Rules**
- While planning you arm it: *stop after beat 3 if something unexpected happens.*
- It stops only for one of these: a new enemy within 5 hexes of one of your units, or a unit of yours that is pinned, broken or stopped when the forecast didn't say so. Otherwise the turn plays on and you keep the stopwatch.
- At the stop you can go on, which is free, or change the orders of at most two unbroken units, from beat 4.
- The first of those two becomes a contact for the enemy, wherever it is.
- The enemy has one too, by the same rules, and decides before it can know your choice.
- One per battle.

**Example.** Your tanks drive down the road. On beat 3 an anti-tank gun appears 3 hexes ahead. Going on costs 6 strength and leaves them pinned. You stop: they fall back with their front to the gun and lose 3, and your mortar puts its shells on the gun instead.

**The choice.** Is this the disaster to use it for, or will a worse one come?

**On the screen.** The film slows down and freezes. A thin light shows what you didn't expect. Two buttons: *Go on* and *New orders*.

**Try first.** Only for you, on one map. If it makes your planning careless, drop it.

**Later.** Earn a second one by predicting an enemy's move correctly.

**Bends:** "you can pause, but not change anything" (section 4).

**For you to decide:** this touches the heart of the game. Does a turn have to be final?

## Flight lines

*L · inspired by Hearts of Iron 4, Red Alert 2 · [#100](https://github.com/tislars/project-freedom/issues/100)*

Draw a straight line across the map. Next turn a plane follows it, beat by beat. Both sides can hear it coming.

**Rules**
- Two flights per battle, not in rain, fog or at night. You draw the line and mark one hex on it. It flies **next** turn.
- The plane does 4 hexes per beat, 6 on a large map, so the length of the line sets the beat.
- The marked hex and the next two along the line are hit like a barrage: attack 3 on soldiers and 4 on vehicles, minus cover or armour, and 4 suppression. Friends too.
- At the start of that turn both sides hear engines, and from which edge. The line stays secret.
- A strike alone doesn't pin. Something else has to finish the job.

**Example.** An enemy column is on the only road. You draw a strike along it. He hears engines in the west and must choose: leave the road and lose a turn, or keep going. Your machine gun fires on beat 2, so that the column is still there when the plane comes on beat 4.

**The choice.** You bet on where the enemy will be in a turn, and then have to make it come true. He bets on where you think he is.

**The enemy** tries two or three lines along the roads. It hears yours, and scatters or not, by its character.

**On the screen.** One button, one line, a marker to slide. In the film only the shadow of the plane crosses the land.

**Try first.** Automatic games with two flights each, on Halden, Brannock and Veldon.

**Bends:** damage without a unit at risk.

**For you to decide:** do planes fit your picture of this war?

## The long fuse

*M · inspired by Commandos · [#101](https://github.com/tislars/project-freedom/issues/101)*

There is a charge under the bridge. You set the clock a turn ahead, and can't change it any more.

**Rules**
- Only on maps that have it. The defender has **one** charge, and secretly chooses its bridge before turn 1. The attacker knows there is one, not where.
- Once, while planning, you set the beat it goes off, this turn or the next. That is final.
- Everyone on the bridge loses 6 strength and breaks. Units on the hexes around it get 6 suppression. Friends too.
- What is left is a wreck. Foot units cross it at half speed, vehicles don't. Engineers repair it in one turn.
- A foot unit of the attacker that stands next to the bridge at the end of a beat finds the charge. If it then spends two beats on the bridge without being pinned, it pulls the charge out.

**Example.** Delay at Tessel. The enemy's tanks can be on the north bridge on turn 2, beat 4. Set it for that moment, and pin them there with a machine gun if they are late. Or wait for the rifles behind them, and risk that the tanks are already over.

**The choice.** Early and safe, or late and rich. A blast behind tanks that have already crossed also closes their way home, which makes it a perfect partner of *Cut off*.

**The enemy** as attacker sends a foot unit first (Oslin), or just drives (Varrick).

**On the screen.** The beat bar grows to two turns, and you slide the fuse along it while the forecast moves.

**Try first.** Tessel only. Compare always early, always late, and the enemy's own choice. If one always wins, the idea fails.

**Bends:** the map changes during a battle.

**For you to decide:** may engineers later place charges themselves, on any map?

## The lost satchel

*M · inspired by Only this game · [#102](https://github.com/tislars/project-freedom/issues/102)*

Let the enemy find your plan. It doesn't have to be true.

**Rules**
- On maps with two or more places. You can write one satchel per battle: *the attack comes at Harsk.*
- One of your units carries it. It is found when an enemy comes within 1 hex, or when that unit breaks or is stormed.
- What it says counts for 3 turns after it is found.
- Each commander has a trust, from 0 to 4: Varrick 3, Oslin 2, Threll 1. With a trust of 2 or more he **acts**: one of his reserves goes to within 3 hexes of that place.
- If he sees your main force somewhere else, his trust drops by 2 and he drops the story.
- Threll writes them too, so papers you find may be lies.

**Example.** The Veldon crossings. Your scouts carry papers about Harsk and drive too close to his rifles. Next turn his tanks leave Aldmoor. Your scouts see them go.

**The choice.** The carrier must risk itself, or be sacrificed. A liar who is caught isn't believed next time. Sometimes the truth is the best lie.

**On the screen.** A typed sheet with one sentence and a red pencil cross. Studying the battle shows: "He believed your papers."

**Try first.** Without a satchel: give the enemy a false belief and see if it moves in a way you would notice.

**Bends:** "clues are never false" (section 5). A satchel says so on its label: *papers can lie.*

**For you to decide:** may the enemy lie to you as well?

## Specialists

*L · inspired by Commandos · [#103](https://github.com/tislars/project-freedom/issues/103)*

Named people with one trick each. One of them joins a unit of yours for a battle.

**Rules**
- You take one along. He or she is attached to a foot unit, isn't a piece of their own, and can act once per battle.
- **Old Pell** knows the river. Until the end of the turn, one river hex next to his unit is a ford for your foot units, at half speed.
- **Ines Tarn** takes the officer. Her unit ends the turn next to an enemy foot unit, outside its front and unseen. That enemy can't get a new order next turn.
- **Corporal Roke** makes a noise. A steady enemy foot unit within 4 hexes that has no target turns one hex side towards him, until it is hit.
- If their unit is destroyed, they are gone, in a campaign for good.
- The enemy commander can have someone too, and the briefing says so.

**Example.** The Orrin has one bridge, and the enemy knows it. Pell takes two rifles units through the river, half a map to the south. The enemy only finds out if someone is looking.

**The choice.** One act in a whole battle, and the unit that does it has to be in a dangerous place.

**On the screen.** A small portrait on the base of the unit. Tap it, and every place where the act works lights up.

**Try first.** Only Pell, on Orrin. He opens a new plan instead of finishing one.

**Bends:** heroes in a game about units.

**For you to decide:** do you want people with a face, or does that break the sober tone?

# New battles

## Quiet hours

*L · inspired by Commandos, XCOM · [#104](https://github.com/tislars/project-freedom/issues/104)*

The battle starts before the enemy knows there is one. You sneak into place, and choose the beat on which everyone opens fire.

**Rules**
- **Quiet.** Enemy units follow fixed postings: sentries turn, patrols walk a loop, others rest. They see 4 hexes in front, resting ones 1. Yours never fire by themselves.
- Watch a unit for a whole turn, and you know its posting.
- Quiet lasts at most 5 turns. Each one brings the enemy's relief a turn closer.
- **Zero hour.** You choose beat 2 or 4. From then on each enemy is surprised until the end of the beat on which it is first hit, and no one after beat 4. Surprised units don't fire, and fire from the front can break them.
- If you are seen earlier, the alarm goes at once, without surprise. The enemy holds for the rest of that turn, and plans as usual from the next.
- You then have to take the place and **hold it against the relief**.

**Example.** Night at Orrin. Three turns of crawling put a machine gun and two rifles units just outside the sentry's view. One more turn would tell you where the patrol goes. It is also the turn in which it could find you.

**The choice.** Every quiet turn gives you a better first blow, and a worse battle after it.

**The enemy** follows its postings and nothing else until the alarm, so it can't cheat. Postings differ each time.

**On the screen.** Muted colours, no drum, soft wedges of sight. On zero hour, sound and colour come back at once.

**Try first.** One map with two sentries, a patrol and a resting tank. If you strike on the same turn three times in a row, it is a puzzle and not a battle.

**Needs:** *The blind side*.

**Bends:** the enemy makes no plan in the first part.

**For you to decide:** how much Commandos do you want: an opening, or whole missions?

## The Duchess

*L · inspired by Red Alert 2 · [#105](https://github.com/tislars/project-freedom/issues/105)*

An enormous railway gun stands on a siding between the armies. Both sides see its countdown.

**Rules**
- The gun is a place on the map, held by whoever has an unbroken foot unit on it. That unit is its crew.
- Each turn with a crew takes 1 off the countdown of 4. At 0 it is loaded. It stays loaded for whoever captures it.
- **Aiming takes a turn.** You choose a target at least 5 hexes away, not one of the places to be won. Both sides see in which of six directions the barrel turns.
- The shell lands on beat 3 of the next turn, if the crew isn't pinned and another unit of yours sees the target. If not, it stays loaded.
- Everyone on the target loses 8 strength and breaks. On the six hexes around it: 3 strength and 8 suppression. Friends too.
- Then the countdown is 4 again.

**Example.** The barrel swings to the north-east, where the enemy has its reserve. He can pull it back, bring it so close to your troops that you don't dare, or put smoke in front of your scouts.

**The choice.** Fire, or keep it loaded, so that he never dares to bring three units together? The crew is a good unit that isn't fighting.

**On the screen.** A brass clock at the top. The barrel lifts, the map goes silent for a beat, a shadow, and then the blast.

**Try first.** On Veldon, away from the villages. Whoever takes the gun first should win at most 60% of automatic games.

**Bends:** the sober tone, a little.

**For you to decide:** how wild may it get? This is the test for more secret weapons.

## A battle that turns

*M · inspired by XCOM · [#106](https://github.com/tislars/project-freedom/issues/106)*

You know the objective from turn 1, and it never changes. So the last turns are often a formality. This gives a battle a second act.

**Rules**
- **A telegram.** The briefing shows three possible side objectives on the map, such as a depot, a cut-off friend or a radio post. On turn 4 both sides learn which one is real.
- Whoever holds it alone at the end of a turn gets its prize, once. The depot: a rifles unit at your edge next turn. The friend: a unit of strength 5 joins you on that spot. The radio post: for two turns you see every enemy that moves, as a contact.
- You can win without it.
- **Break off.** From halfway, you can call off a battle you are losing. From then on you win nothing, but if half of your remaining units get out over your own edge, you have *withdrawn in good order*. In a campaign that costs less than a defeat.

**Example.** Halden, turn 4. The village is almost yours. The telegram says a cut-off unit is in the farm to the south. Your tanks can be there in one turn, or finish the village.

**The choice.** Every prize costs troops you need for the real objective. Before turn 4 you can gamble, and stand near two of the three.

**The enemy** weighs the prize like a cache. Varrick always goes, Oslin only if it is safe.

**On the screen.** Three pencilled question marks. On turn 4 a telegram slides onto the map, and two of them are crossed out.

**Try first.** The telegram, on Halden and Ostrel. If going for it is always right or never right, change the prizes.

**Bends:** something you don't know beforehand. All three possibilities are shown openly, and both sides learn it together.

**For you to decide:** is that open enough, or does it feel like a dice roll?

## The long way round

*M · inspired by Hearts of Iron 4 · [#107](https://github.com/tislars/project-freedom/issues/107)*

A unit can leave the map and come back somewhere else, two turns later.

**Rules**
- Large maps have marked roads that leave the map. Each pair of exits belongs together, and both sides know them.
- A unit that ends a turn on one can go. It returns two turns later at the other end, on the first free hex, ready for orders.
- If an enemy stands there, it waits outside. If the enemy *watches* the spot, it comes in anyway.
- Whoever sees it leave knows what left and when it can be back.
- A unit on its way still counts as yours, so you haven't lost. It can't take part in anything.

**Example.** At Veldon your tanks drive off the map in the south in full view. The enemy has two turns to turn a gun to the road where they will appear. Or was that what you wanted?

**The choice.** Two turns without that unit, for a place where it may win the battle.

**The enemy** looks two turns ahead, which is just enough to plan this.

**On the screen.** A dotted arrow off the edge of the map, with "back on turn 7".

**Try first.** One pair of exits on Veldon.

**Bends:** nothing. It uses the rules for reinforcements.

**For you to decide:** only on large maps, or everywhere?

## Choose your force

*M · inspired by Red Alert 2, Hearts of Iron 4 · [#108](https://github.com/tislars/project-freedom/issues/108)*

You see the map, the weather and who commands the enemy. Then you choose which units you bring.

**Rules**
- A third mode next to *Battle* and *Supply battle*. Each side has 100 supplies, for 6 to 9 units.
- Prices as in a supply battle, and 14 for the anti-tank gun. What you don't spend is lost.
- You place them yourself in your starting area.
- The enemy chooses at the same time, from three lists that fit its commander. You know the three lists, not which one it is.
- You can keep your favourite forces under a name.

**Example.** Against Varrick in the rain. Two of his three lists have three tanks or more, but tanks are slow in the mud. Do you bring two anti-tank guns, or do you trust the rain and take infantry?

**The choice.** The planning begins before turn 1: read the man and the ground, and bet on it.

**On the screen.** The map with your units in a row below it, a price at each, and plus and minus as when you call in units.

**Try first.** On Halden and Ostrel. Automatic games between the lists should show that none wins more than 60%.

**Bends:** nothing much. It is also groundwork for a campaign.

**For you to decide:** free choice, or pick from three ready-made forces?

# The war

## The long front

*XL · inspired by Hearts of Iron 4 · [#109](https://github.com/tislars/project-freedom/issues/109)*

Replaces the planned run of seven battles. A small theatre, five weeks, two armies. You draw arrows between regions as you do in battle, and both sides move at once. Where arrows meet, you fight, **with exactly the units that got there**.

**Rules**
- Six regions, each one of our maps: Kestrel and Brannock are yours, Corvane and Ostrel are nobody's, Sorrel and Halden are the enemy's. Regions that touch are linked, in two rows of three.
- Each side has 10 named units in columns of 2 to 4. Each week a column moves one link, or stays. Only tanks and scouts: two links.
- You lead one battle a week yourself. The computer fights the others for both sides, by the real rules.
- A side with far fewer units gets another task: delay or break out, instead of take or hold.
- A column that arrives over a second road comes in on turn 4.
- **Supply:** a region linked to your railhead lets units recover 3 strength a week. Cut off, they recover nothing.
- A beaten column without a way back is captured. The first time it returns after two weeks, at half strength.
- Two regions have a prize for whoever holds them: a railway that brings a new unit, and a radio post that shows where one enemy column goes.
- You win by taking Halden, and lose if Brannock falls. After week 5 it counts who holds more. It ends as soon as one side can't win any more.

**Example.** A large enemy column stands in Corvane. You hold Kestrel and Ostrel, and your two tanks slip into empty Sorrel. Next week that column has no supply and no way home, and you can choose to fight that battle yourself.

**The choice.** Large columns win battles, small ones close roads. Which battle do you lead, and which do you leave to someone else? When is ground worth your veterans?

**The enemy** plays by the same rules and sees only neighbouring regions.

**On the screen.** One painted map. Drag columns, hold *Execute the week*, and all arrows move.

**Try first.** On paper and in a script: 100 campaigns by the computer. If more than half of the battles are worse than 2 against 1, or most campaigns are decided by week 3, change it before anything is drawn.

**Bends:** section 7 of the design, completely.

**For you to decide:** is this the campaign you want instead of a run with branches? It is the largest decision in this list.

## Veterans

*L · inspired by XCOM · [#110](https://github.com/tislars/project-freedom/issues/110)*

A unit that survives learns something new to *do*. Never a higher number.

**Rules**
- After two battles a unit chooses one of two paths, and gets its first skill. After four it gets the second.
- The enemy commander has veterans too, and you see their mark when they are identified.

| Unit | Path | First | Second |
| --- | --- | --- | --- |
| Rifles | Raiders | *Follow through:* after a storm, walk one hex further | *Prisoners:* after a storm, see that enemy's order next turn |
| Rifles | Diggers | *Leave the trench:* the next friend on your hex is dug in at once | *Last out:* fall back and still fire on beat 6 |
| Machine gun | Watchmen | *Swing round:* change your front on a beat you choose | *Long lane:* a fire lane of four hexes |
| Machine gun | Carriers | *Relieve:* swap places with a friend next to you | *Ride along:* can ride on tanks |
| Scouts | Shadows | *Lie low:* in cover and holding, only seen from the next hex | *Read on:* see where a watched enemy is going |
| Scouts | Decoys | *Noise:* stand still with a roaring engine that is heard like any other | *Slip away:* once per turn, back off 2 hexes when an enemy comes within 2 |
| Tanks | Breakers | *Roll on:* overrun pinned units too | *Smoke pots:* once per battle, smoke on your own hex |
| Tanks | Hunters | *On the move:* fire once while driving | *Wait for steel:* an ambush only for vehicles |

**Example.** 2nd Rifles are Diggers. They leave a wood, a machine gun walks in, and it is dug in from the first beat.

**The choice.** Two skills at most, on a unit you can lose tomorrow. Do you still send it in first?

**Try first.** Two rifles units and one machine gun with a skill each on Halden, without a campaign. If you plan your turn around a skill, it works.

**Needs:** a campaign, to matter. *Long lane*, *Ride along* and *Roll on* need their own ideas first.

**Bends:** nothing. It fills in what section 7 promises.

**For you to decide:** which skills make you want that unit?

## Survivors

*M · inspired by XCOM · [#111](https://github.com/tislars/project-freedom/issues/111)*

A unit that is shot to zero isn't simply gone. Its survivors lie on that hex for two turns.

**Rules**
- An unbroken, unpinned unit that ends its turn there picks them up. No carrying, no hospital.
- **Your own:** the unit that picks them up gets 2 strength, up to 10. In a campaign the lost unit lives on with its name at strength 3, and misses the next battle.
- **The enemy's:** they talk. You learn where the two nearest enemies are that you hadn't seen.
- A unit destroyed because it was surrounded falls into enemy hands at once.
- You always know where your own are. You see enemy survivors only while you see the hex.

**Example.** 3rd Rifles are lost in front of Halden, one hex from the road. Your tanks can reach them this turn, instead of the flank. The enemy's machine gun can see the spot, and he knows that you will want to come.

**The choice.** A detour for a name you know, or go on. You can also leave the enemy's survivors as bait.

**The enemy** treats them like a cache. Oslin fetches his people, Varrick leaves them, and Threll waits next to them.

**On the screen.** A small flat stretcher, with two dots that go out.

**Try first.** Together with the first version of a campaign. In a single battle the reward is thin.

**Bends:** "destroyed units do not return" (section 7).

**For you to decide:** does this make a loss exciting, or does it take the sting out?

## His file on you

*M · inspired by XCOM, only this game · [#112](https://github.com/tislars/project-freedom/issues/112)*

One enemy commander follows you through the campaign and writes down your habits. You can read his file. So you can also write in it.

**Rules**
- Three lines: you storm early or late in a battle, you attack in one group or in two, you lead with tanks or with infantry.
- Only what his troops saw goes in, as a stamp. He keeps the last five of each.
- Four of five the same is a **conviction**. He then counts on it in his planning, and prepares for it visibly with a unit he already has. The briefing says so.
- If he is wrong twice in a row, he tears out that page.
- You can always read all of it. He knows nothing that isn't in there.

**Example.** "He leads with tanks. He always does." His anti-tank gun stands forward on the road. This time your infantry comes first, through the woods.

**The choice.** Play your best move now, or teach him something false in a battle you have already won, and use it in the last one. A habit is usually a habit because it works.

**On the screen.** A brown folder with his portrait, three typed lines, stamps, and one sentence in his own voice.

**Try first.** Only keep the file and show it, for five battles. If no line ever reaches four of five, choose other lines.

**Needs:** a campaign, or a series of battles against the same commander.

**Bends:** nothing. He gets no secret knowledge.

**For you to decide:** would you change how you play because of this?

# What comes first

Several ideas need the same groundwork, which is best built with the first idea that uses it:

| Groundwork | Used by |
| --- | --- |
| An order can start on an event, not only on a beat | The signal |
| Things on the map that each side remembers as last seen, as with supply caches | Leave the gun, Fire lane, The long fuse, The lost satchel, Survivors |
| A turn that can stop after beat 3, also in the save and the playback | The stopwatch |
| Orders of a side instead of a unit, as with buying | Flight lines, Command points |
| A battle that starts from a given list of units | Choose your force, Veterans, The long front |

The enemy's thinking time needs watching. A plan took 116 ms on average in a test on the computer, against 54 ms on the tablet in v0.5 (ADR-020). Those were different machines, so measure it on the tablet before adding more kinds of plans.

# Left out, and why

| Idea | Why not now |
| --- | --- |
| Tap the enemy's telephone and read all orders | It solves the puzzle the game is about. *Codewords* is the version that keeps it |
| Cutting telephone wires, orders by runner | Mostly a tax on giving orders. The enemy changes most orders each turn, so it would freeze |
| Making a turn longer or shorter in secret | It cancels good plans that end on beat 6, and nobody can see it coming |
| A drilling machine under the front | Takes most of an 8-turn battle. Perhaps the surprise of one mission |
| A loudspeaker van that turns broken enemies | Losing a unit to the enemy feels like theft, and it helps who is already winning |
| Spies in your colours among stragglers | Always shooting is the right answer |
| Two armies with their own rules | Doubles the balance work. First let *Veterans* show which differences are fun |
| Two battles at the same time | Four units per map is too few to pin, flank and hold. *The long way round* keeps the good part |
| Sealed plans that start before the clock | Two turns with nothing to decide |
| A raid with four people, timetables and bodies | A second game. First see if *Quiet hours* is fun, then take its best parts |
| Night turns before a battle on the same map | Good, but needs *The blind side* and a campaign |
| A theatre with buildings and a focus tree | Only makes sense once *The long front* works |
| A front of three sectors with a pressure number | The fallback if *The long front* fails on paper |

# What was tested

- *The blind side* and *Cut off* were tried in a copy of the game, on four and two maps: 30 automatic games per map with and without the rule, in summer only. The attacker won about as often as before, with Kestrel as the one to watch. Thirty games leave about 9 percentage points of error, so this only shows that nothing collapses.
- *Codewords*: in automatic games the enemy used 3.4 kinds of plan per battle, and on 59% of the turns one you had met before.
- Everything else comes from reading the rules and calculating by hand. **No idea has been played by a person**, so all numbers are starting values.
